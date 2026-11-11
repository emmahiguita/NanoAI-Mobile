// nano_m3_drawer_tools_section.dart — Sección de herramientas del Drawer estilo iOS.
// QUÉ HACE: Agrupa los accesos a Chat, Navegador, WhatsApp y MCP.
// CÓMO FUNCIONA: Despliega Inset Grouped card limpia con NanoIosDrawerTile.
// POR QUÉ: Diseño minimalista estilo iOS sin textos largos innecesarios (< 70 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'nano_ios_drawer_section.dart';
import 'nano_ios_drawer_tile.dart';

class NanoM3DrawerToolsSection extends StatelessWidget {
  const NanoM3DrawerToolsSection({
    super.key,
    required this.onOpenChat,
    required this.onOpenBrowser,
    required this.onOpenWhatsApp,
    required this.onOpenMcp,
    this.onOpenDesktop,
  });

  final VoidCallback onOpenChat;
  final VoidCallback onOpenBrowser;
  final VoidCallback onOpenWhatsApp;
  final VoidCallback onOpenMcp;
  final VoidCallback? onOpenDesktop;

  @override
  Widget build(BuildContext context) {
    return NanoIosDrawerSection(
      title: 'Herramientas',
      children: [
        NanoIosDrawerTile(
          icon: CupertinoIcons.chat_bubble_2_fill,
          iconColor: const Color(0xFF007AFF),
          title: 'Chat Multimodal',
          showDivider: true,
          onTap: onOpenChat,
        ),
        NanoIosDrawerTile(
          icon: CupertinoIcons.compass_fill,
          iconColor: const Color(0xFFFF9500),
          title: 'Navegador Web',
          showDivider: true,
          onTap: onOpenBrowser,
        ),
        NanoIosDrawerTile(
          icon: CupertinoIcons.bubble_left_bubble_right_fill,
          iconColor: const Color(0xFF34C759),
          title: 'WhatsApp y Mensajes',
          showDivider: true,
          onTap: onOpenWhatsApp,
        ),
        NanoIosDrawerTile(
          icon: CupertinoIcons.link,
          iconColor: const Color(0xFF5856D6),
          title: 'Skills MCP',
          showDivider: false,
          onTap: onOpenMcp,
        ),
      ],
    );
  }
}
