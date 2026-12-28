// automation_tools_grouped_card.dart — Lista abierta de accesos diarios en Inicio.
//
// QUÉ HACE:
// Despliega únicamente los accesos de uso diario que NO duplican el Dock inferior,
// el FAB del búho ni el hub técnico de Ajustes (Chat IA, Navegador, WhatsApp Web y
// Estudio de Video en escritorio).
//
// CÓMO FUNCIONA:
// Renderiza filas monocromas [AutomationRowItem] en móvil o grilla Bento en pantallas
// >= 480dp, manteniendo el diseño ejecutivo limpio y sin submenús técnicos repetidos.
//
// POR QUÉ EXISTE:
// Conserva Inicio simple y enfocado en operación diaria (< 120 líneas, SRP).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/nano_motion.dart';
import '../automation_visual_theme.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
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

  /// Construye únicamente accesos diarios sin duplicar Dock, FAB ni Ajustes.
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
        icon: CupertinoIcons.chat_bubble_2,
        title: 'Chat IA',
        subtitle: 'Conversación y asistentes',
        onTap: onChatTap ?? () => context.go('/chat'),
      ),
      _DesktopToolEntry(
        icon: CupertinoIcons.compass,
        title: 'Navegador',
        subtitle: 'Web, Escudos y Modo Música',
        onTap: onBrowserTap ?? () => context.go('/browser'),
      ),
      _DesktopToolEntry(
        icon: CupertinoIcons.sparkles,
        title: 'Studio Bot',
        subtitle: 'Bots personalizados y automatizaciones',
        onTap: () => context.push('/automation/bot-studio'),
      ),
      _DesktopToolEntry(
        icon: CupertinoIcons.globe,
        title: 'WhatsApp Web',
        subtitle: 'Sesión sincronizada',
        onTap: onWhatsAppWebTap ?? () => WhatsAppWebScreen.navigateTo(context),
      ),
      if (isDesktopHost)
        _DesktopToolEntry(
          icon: CupertinoIcons.videocam,
          title: 'Estudio de Video',
          subtitle: 'Edición local con FFmpeg',
          onTap: () => context.push('/video-studio'),
        ),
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
                iconColor: entries[i].iconColor,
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
