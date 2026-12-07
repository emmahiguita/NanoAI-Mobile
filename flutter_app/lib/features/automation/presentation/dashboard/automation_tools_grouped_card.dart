// automation_tools_grouped_card.dart — Lista abierta de Herramientas sin card.
//
// QUÉ HACE:
// Despliega las herramientas operativas principales de Nano Mobile en una lista abierta
// con iconos vectoriales limpios sin fondo y separadores físicos de 1px.
//
// CÓMO FUNCIONA:
// Renderiza filas [AutomationRowItem] en Column directa con divisores alineados
// al inicio del texto.
//
// POR QUÉ:
// Mantiene la sección Herramientas limpia, sin tarjetas ni opciones no solicitadas (< 200 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/nano_motion.dart';
import '../automation_visual_theme.dart';
import '../widgets/nano_qa_report_sheet.dart';
import 'automation_row_item.dart';

part 'automation_tools_desktop_grid.part.dart';

class AutomationToolsGroupedCard extends StatelessWidget {
  const AutomationToolsGroupedCard({
    super.key,
    this.onMcpTap,
    this.onAiWebTap,
    this.onChatTap,
    this.onWhatsAppWebTap,
    this.onBrowserTap,
    this.onTerminalTap,
    this.onSettingsTap,
  });

  final VoidCallback? onMcpTap;
  final VoidCallback? onAiWebTap;
  final VoidCallback? onChatTap;
  final VoidCallback? onWhatsAppWebTap;
  final VoidCallback? onBrowserTap;
  final VoidCallback? onTerminalTap;
  final VoidCallback? onSettingsTap;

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
      indent: 44,
      endIndent: 4,
      color: dividerColor,
    );

    final isDesktopHost =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);

    final entries = <_DesktopToolEntry>[
      _DesktopToolEntry(
        icon: CupertinoIcons.link,
        title: 'Conexiones y API',
        subtitle: 'Proveedores, claves y MCP',
        onTap: onMcpTap,
      ),
      _DesktopToolEntry(
        icon: CupertinoIcons.chat_bubble_2,
        title: 'Chat IA',
        subtitle: 'Conversaciones con modelos y agentes',
        onTap: onChatTap,
      ),
      if (onWhatsAppWebTap != null)
        _DesktopToolEntry(
          icon: CupertinoIcons.chat_bubble,
          title: 'WhatsApp Web',
          subtitle: 'Automatización y sincronización web',
          onTap: onWhatsAppWebTap,
        ),
      _DesktopToolEntry(
        icon: CupertinoIcons.compass,
        title: 'Navegador',
        subtitle: 'Explora la web con asistencia',
        onTap: onBrowserTap,
      ),
      if (onTerminalTap != null)
        _DesktopToolEntry(
          icon: CupertinoIcons.chevron_left_slash_chevron_right,
          title: isDesktopHost ? 'Terminal y Shell' : 'Terminal Linux',
          subtitle: 'Comandos y entorno de ejecución',
          onTap: onTerminalTap,
        ),
      if (isDesktopHost)
        _DesktopToolEntry(
          icon: CupertinoIcons.videocam,
          title: 'Estudio de Video',
          subtitle: 'Edición local con FFmpeg en tu PC',
          onTap: () => context.push('/video-studio'),
        ),
      if (onSettingsTap != null) ...[
        _DesktopToolEntry(
          icon: CupertinoIcons.checkmark_shield,
          title: 'Estudio QA y Flujos',
          subtitle: 'Escanea apps, scripts e historial QA',
          onTap: () => NanoQaReportSheet.show(context),
        ),
        _DesktopToolEntry(
          icon: CupertinoIcons.slider_horizontal_3,
          title: 'Ajustes del sistema',
          subtitle: 'Configuración y preferencias',
          onTap: onSettingsTap,
        ),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 480) {
          return _AutomationToolsDesktopGrid(entries: entries, visual: visual);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0) buildDivider(),
              AutomationRowItem(
                icon: entries[i].icon,
                title: entries[i].title,
                subtitle: entries[i].subtitle,
                onTap: entries[i].onTap,
              ),
            ],
          ],
        );
      },
    );
  }
}
