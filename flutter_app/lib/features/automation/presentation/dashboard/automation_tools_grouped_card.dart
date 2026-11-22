// automation_tools_grouped_card.dart — Lista abierta de Herramientas sin card.
//
// QUÉ HACE:
// Despliega todas las herramientas operativas de Nano Mobile en una lista abierta
// con iconos vectoriales monocromáticos limpios sin fondo y separadores físicos de 1px,
// incluyendo Flasheador y Sistema, Estudio Documental, Gestor de Skills y Modo Desarrollador.
//
// CÓMO FUNCIONA:
// Renderiza filas [AutomationRowItem] en Column directa con divisores alineados
// al inicio del texto y despacha navegación directa hacia cada módulo.
//
// POR QUÉ:
// Conecta todos los módulos de herramientas y flasheador eliminando componentes
// huérfanos o zombis (< 200 líneas, SRP).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_transitions.dart';
import '../automation_visual_theme.dart';
import '../screens/automation_dev_screen.dart';
import 'automation_row_item.dart';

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

    void pushScreen(Widget screen) {
      Navigator.of(context).push(nanoGlassPageRoute<void>(builder: (_) => screen));
    }

    final tools = <Widget>[
      AutomationRowItem(
        icon: CupertinoIcons.link,
        title: 'Conexiones y API',
        subtitle: 'Proveedores, claves y MCP',
        onTap: onMcpTap,
      ),
      buildDivider(),
      AutomationRowItem(
        icon: CupertinoIcons.chat_bubble_2,
        title: 'Chat IA',
        subtitle: 'Conversaciones con modelos y agentes',
        onTap: onChatTap,
      ),
      if (onWhatsAppWebTap != null) ...[
        buildDivider(),
        AutomationRowItem(
          icon: CupertinoIcons.chat_bubble,
          title: 'WhatsApp Web',
          subtitle: 'Automatización y sincronización web',
          onTap: onWhatsAppWebTap,
        ),
      ],
      buildDivider(),
      AutomationRowItem(
        icon: CupertinoIcons.compass,
        title: 'Navegador',
        subtitle: 'Explora la web con asistencia',
        onTap: onBrowserTap,
      ),
      if (onTerminalTap != null) ...[
        buildDivider(),
        AutomationRowItem(
          icon: CupertinoIcons.chevron_left_slash_chevron_right,
          title: 'Terminal Linux',
          subtitle: 'Comandos y entorno de ejecución',
          onTap: onTerminalTap,
        ),
      ],
      buildDivider(),
      AutomationRowItem(
        icon: CupertinoIcons.bolt_horizontal_circle,
        title: 'Flasheador y Sistema',
        subtitle: 'Sideload APK, particiones A/B, bootloader y Shizuku-ADB',
        onTap: () => pushScreen(const NanoFlasherToolsScreen()),
      ),
      buildDivider(),
      AutomationRowItem(
        icon: CupertinoIcons.doc_text_search,
        title: 'Estudio Documental',
        subtitle: 'Escáner PDF/Office, RAG, lógica y calculadora',
        onTap: () => pushScreen(const DocumentStudioScreen()),
      ),
      buildDivider(),
      AutomationRowItem(
        icon: CupertinoIcons.square_stack_3d_up,
        title: 'Gestor de Skills',
        subtitle: 'Importar SKILL.md, plantillas y flujos verificados',
        onTap: () => pushScreen(const SkillManagerScreen()),
      ),
      buildDivider(),
      AutomationRowItem(
        icon: CupertinoIcons.wrench,
        title: 'Modo Desarrollador y Consola',
        subtitle: 'Activar opciones de desarrollador, permisos y benchmarks',
        onTap: () => pushScreen(const AutomationDevScreen()),
      ),
      if (onSettingsTap != null) ...[
        buildDivider(),
        AutomationRowItem(
          icon: CupertinoIcons.slider_horizontal_3,
          title: 'Ajustes del sistema',
          subtitle: 'Configuración y preferencias',
          onTap: onSettingsTap,
        ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: tools,
    );
  }
}
